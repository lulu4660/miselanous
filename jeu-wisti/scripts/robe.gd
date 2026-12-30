class_name Robe
extends RefCounted
## Les matières de Wisti : sa peau peinte, ses mèches, ses yeux, ses moustaches,
## et ce qu'ils reflètent autour de lui.

## Ce qui a des trous (mèches, feuilles, herbe) se dessine après le reste : la carte graphique
## écarte alors d'elle-même tout ce qui est caché, sans rien calculer.
const DERNIER := 20
const PLI := 32
const PALIERS := [2000.0, 620.0]  ## au-dessus : sa peau entière, puis la première allégée
const PARTS := [0.25]  ## celles de son poil (essais/fait_paliers.gd)
const CLAIR := 0.227  ## de loin, la première part suffit : ses mèches y sont plus larges
const PLEIN := 0.45  ## même tout près : au-delà, on ne voit plus la différence
const MOUSTACHES_BLANCHES := Vector3(0.62, 0.60, 0.56)  ## celles de Bibou
## Les chats du refuge : la couleur de leurs yeux, la part de rondeur (la forme de Bibou), et s'ils
## ont le poitrail blanc, le duvet de leurs oreilles. Leurs robes sont peintes par atelier/robes.py.
const AUTRES := {
	roux =
	{
		iris = Vector4(1.20, 0.86, 0.60, 0),
		ronde = 0.7,
		blanc = true,
		duvet = Vector3(5.6, 4.6, 3.6)
	},
	ecaille =
	{
		iris = Vector4(0.80, 1.08, 1.05, 0),
		ronde = 0.35,
		blanc = true,
		duvet = Vector3(5.6, 5.0, 4.4)
	},
	gris =
	{
		iris = Vector4(1.42, 0.92, 0.42, 0),
		ronde = 1.0,
		blanc = false,
		duvet = Vector3(2.2, 2.6, 3.0)
	},
	tigre =
	{
		iris = Vector4(0.86, 1.08, 0.90, 0),
		ronde = 0.4,
		blanc = true,
		duvet = Vector3(4.4, 3.9, 3.2)
	},
}

## Pour les essais en petite fenêtre : compter les chats comme sur un vrai écran.
static var loupe := 1.0
static var _plis := {}


static func habille(c: Chat) -> void:
	var bibou := c.qui == "bibou"
	var autre: Dictionary = AUTRES.get(c.qui, {})
	var couleurs := c.qui != "wisti"
	for nom: String in ["pelage", "poils"]:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/%s%s.gdshader" % [nom, "_couleurs" if couleurs else ""])
		if autre:
			m.set_shader_parameter("robe_couleur", load("res://textures/robes/%s.png" % c.qui))
			m.set_shader_parameter("duvet_teinte", autre.duvet)
		elif bibou:
			m.set_shader_parameter("robe_couleur", _prive("bibou_robe.png"))
		else:
			_photo(m, "peau_photo", _prive("visage.png"))
		c._robe.append(m)
	c._robe[0].render_priority = -DERNIER  # il cache ce qui est derrière lui
	c._robe[1].render_priority = DERNIER
	c._robe[0].set_shader_parameter("coups", load("res://textures/coups_poil.png"))
	var iris: Texture2D = _prive("bibou_iris.png" if bibou else "iris.png")
	for mi: MeshInstance3D in c.squelette.find_children("*", "MeshInstance3D", true, false):
		mi.extra_cull_margin = 0.3
		var forme := mi.find_blend_shape_by_name("bibou")
		if forme >= 0 and couleurs:  # sa forme à lui, une fois pour toutes
			mi.set_blend_shape_value(forme, autre.get("ronde", 1.0))
		if mi.name.begins_with("Wisti"):
			mi.material_override = c._robe[0]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			c._peaux.append(mi)
		elif mi.name.begins_with("Poils") or mi.name.begins_with("Crete"):
			mi.material_override = c._robe[1]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			c._poils.append(mi)
		elif mi.name.begins_with("Oeil"):
			var o := ShaderMaterial.new()
			o.shader = load("res://shaders/oeil.gdshader")
			o.set_shader_parameter("tache", 1.0 if mi.name.ends_with("R") else 0.0)
			mi.material_override = o
			if autre:
				o.set_shader_parameter("teinte_iris", autre.iris)
			else:
				_photo(o, "iris_photo", iris)
			if couleurs:  # ses pupilles sont toutes noires
				o.set_shader_parameter("fond_pupille", Vector3(0.0012, 0.0013, 0.0014))
				o.set_shader_parameter("murs_vus", 0.30)
				o.set_shader_parameter("larme", 0.05)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			c._oeil.append(o)
		else:
			var w := ShaderMaterial.new()
			w.shader = load("res://shaders/moustaches.gdshader")
			w.render_priority = DERNIER
			if couleurs:
				w.set_shader_parameter("couleur", MOUSTACHES_BLANCHES)
				w.set_shader_parameter("duvet", 0.09 * autre.duvet.x if autre else 0.05)
			mi.material_override = w
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# son ombre au soleil : celle de sa silhouette
	c._peaux.sort_custom(func(a: Node, b: Node) -> bool: return a.name.length() < b.name.length())
	# Poils_0 (les mêmes que la première part, en plus simple), 1, 2, et la crête
	c._poils.sort_custom(_avant)
	c._maille = c._peaux[0]
	c._souples.assign(c._peaux + c._poils)
	recule(c, 1000.0)
	var ombre := silhouette(c)
	ombre.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	ombre.extra_cull_margin = 0.3
	c.squelette.add_child(ombre)
	ombre.skeleton = NodePath("..")


static func _avant(a: Node, b: Node) -> bool:
	return str(a.name).replace("Crete", "Z") < str(b.name).replace("Crete", "Z")


## Plus il est petit à l'écran, moins on lui met de points : ce qui est plus fin que l'écran ne se
## voit pas, et coûte. grand : combien de points de l'écran fait un mètre, là où il est.
static func recule(c: Chat, grand: float) -> void:
	c._grand = grand if absf(grand / c._grand - 1.0) > 0.04 else c._grand
	var d := clampf(remap(c._grand, 1250.0, 2400.0, CLAIR, PLEIN), CLAIR, PLEIN)
	if c._densite != d:
		c._densite = d
		c._robe[1].set_shader_parameter("densite", d)
	var palier := 2
	while palier > 0 and grand > PALIERS[palier - 1] * (0.92 if c._palier < palier else 1.08):
		palier -= 1
	c._palier = palier
	for i in c._peaux.size():
		_montre(c, c._peaux[i], i == palier)
	_montre(c, c._poils[0], d <= CLAIR)
	_montre(c, c._poils[1], d > CLAIR)
	_montre(c, c._poils[2], d * 1.1 > PARTS[0])
	_montre(c, c._poils[3], c._crete > 0.002)


## Montre ou cache un morceau de lui. Caché, il ne coûte rien ; il reprend sa forme en revenant.
static func _montre(c: Chat, mi: MeshInstance3D, oui: bool) -> void:
	if mi.visible == oui:
		return
	mi.visible = oui
	if mi == c._maille:
		return  # toujours à jour : les autres se règlent sur elle
	if oui:
		c._souples.append(mi)
		for k in mi.mesh.get_blend_shape_count():
			mi.set_blend_shape_value(k, c._maille.get_blend_shape_value(k))
	else:
		c._souples.erase(mi)


## Il est vu de là, avec cette caméra.
static func vu_par(c: Chat, camera: Camera3D) -> void:
	if not camera:
		return
	var vue := camera.get_viewport()
	var haut := vue.get_visible_rect().size.y
	if vue is SubViewport:
		haut = (vue as SubViewport).size.y * vue.scaling_3d_scale
	var loin := maxf(
		camera.global_position.distance_to(c.global_position + Vector3(0, 0.2, 0)), 0.2
	)
	recule(c, loupe * haut / (2.0 * loin * tan(deg_to_rad(camera.fov) * 0.5)))


## Sa silhouette, légère, avec les mêmes os et les mêmes formes que lui : pour dessiner ses ombres.
static func silhouette(c: Chat) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = load("res://modeles/silhouette.res")
	mi.skin = c._maille.skin
	for k in mi.mesh.get_blend_shape_count():
		mi.set_blend_shape_value(k, c._maille.get_blend_shape_value(k))
	c._souples.append(mi)
	return mi


static func rend_silhouette(c: Chat, mi: MeshInstance3D) -> void:
	c._souples.erase(mi)


## Entre ses pattes avant, la lumière n'entre pas : noir sur noir, rien ne se voit ; sur un poitrail
## blanc, si.
static func ombre_le_poitrail(c: Chat) -> void:
	if c.qui == "bibou" or AUTRES.get(c.qui, {}).get("blanc", false):
		var p := (c._os("avantbras.L") + c._os("avantbras.R")) * 0.5
		c._robe[0].set_shader_parameter("entre_pattes", p)


## Ce que son poil (murs) et ses yeux (loin) reflètent autour de lui.
static func reflete(c: Chat, loin: Texture2D, teinte := Vector3.ONE) -> void:
	for m in c._robe:
		m.set_shader_parameter("murs", plie(loin))
		m.set_shader_parameter("teinte_autour", teinte)
	for m in c._oeil:
		m.set_shader_parameter("piece_autour", loin)
		m.set_shader_parameter("teinte_autour", teinte)


## Le quartier tout autour, flou, plié sur un octaèdre : voir plie() et deplie() dans
## shaders/rayons/atlas.gdshaderinc. Un point de plus tout autour, pris de l'autre côté du pli.
static func plie(tour: Texture2D) -> Texture2D:
	if _plis.has(tour.resource_path):
		return _plis[tour.resource_path]
	var im := tour.get_image()
	if im.is_compressed():
		im.decompress()
	im.convert(Image.FORMAT_RGBAF)
	while im.get_width() > 96:
		im.resize(im.get_width() / 2, im.get_height() / 2, Image.INTERPOLATE_BILINEAR)
	var r := Image.create_empty(PLI + 2, PLI + 2, false, Image.FORMAT_RGBAF)
	for y in PLI + 2:
		for x in PLI + 2:
			var d := _deplie(Vector2(x - 0.5, y - 0.5) / PLI)
			var u := fposmod(atan2(d.x, -d.z) / TAU + 0.5, 1.0) * im.get_width()
			var v := acos(clampf(d.y, -1.0, 1.0)) / PI * im.get_height()
			r.set_pixel(
				x, y, im.get_pixel(int(u) % im.get_width(), mini(int(v), im.get_height() - 1))
			)
	r.convert(Image.FORMAT_RGBAH)
	_plis[tour.resource_path] = ImageTexture.create_from_image(r)
	return _plis[tour.resource_path]


static func _deplie(q: Vector2) -> Vector3:
	q = q * 2.0 - Vector2.ONE
	if absf(q.x) > 1.0:
		q = Vector2(signf(q.x) * 2.0 - q.x, -q.y)
	if absf(q.y) > 1.0:
		q = Vector2(-q.x, signf(q.y) * 2.0 - q.y)
	var y := 1.0 - absf(q.x) - absf(q.y)
	if y < 0.0:
		var s := Vector2(-1.0 if q.x < 0.0 else 1.0, -1.0 if q.y < 0.0 else 1.0)
		q = (Vector2.ONE - Vector2(absf(q.y), absf(q.x))) * s
	return Vector3(q.x, y, q.y).normalized()


## La nuit, on voit quand même un chat noir : l'œil de celui qui regarde s'est habitué.
static func adapte(c: Chat, force: float) -> void:
	for m in c._robe + c._oeil:
		m.set_shader_parameter("adapte", force)


## Lampes éteintes, ses yeux renvoient la lumière de ton écran.
static func brille(c: Chat, force: float) -> void:
	for m in c._oeil:
		m.set_shader_parameter("brille", force)


## Textures tirées des vraies photos de Wisti : hors du dépôt, et le jeu marche sans elles.
static func _prive(nom: String) -> Texture2D:
	var chemin := "res://prive/" + nom
	return load(chemin) if ResourceLoader.exists(chemin) else null


static func _photo(m: ShaderMaterial, nom: String, image: Texture2D) -> void:
	if image:
		m.set_shader_parameter(nom, image)
		m.set_shader_parameter("photo", 1.0)
