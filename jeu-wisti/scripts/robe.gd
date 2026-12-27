class_name Robe
extends RefCounted
## Les matières de Wisti : sa peau peinte, ses mèches, ses yeux, ses moustaches,
## et ce qu'ils reflètent autour de lui.

## Ce qui a des trous (mèches, feuilles, herbe) se dessine après le reste : la carte graphique
## écarte alors d'elle-même tout ce qui est caché, sans rien calculer.
const DERNIER := 20
const MOUSTACHES_BLANCHES := Vector3(0.62, 0.60, 0.56)  ## celles de Bibou


static func habille(c: Chat) -> void:
	var bibou := c.qui == "bibou"
	for nom: String in ["pelage", "poils"]:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/%s%s.gdshader" % [nom, "_couleurs" if bibou else ""])
		if bibou:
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
		if forme >= 0 and bibou:  # sa forme à lui, une fois pour toutes
			mi.set_blend_shape_value(forme, 1.0)
		if mi.name.begins_with("Wisti"):
			c._maille = mi
			c._souples.append(mi)
			mi.material_override = c._robe[0]
		elif mi.name.begins_with("Poils"):
			mi.material_override = c._robe[1]
			c._souples.append(mi)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif mi.name.begins_with("Oeil"):
			var o := ShaderMaterial.new()
			o.shader = load("res://shaders/oeil.gdshader")
			o.set_shader_parameter("tache", 1.0 if mi.name.ends_with("R") else 0.0)
			mi.material_override = o
			_photo(o, "iris_photo", iris)
			if bibou:  # ses pupilles sont toutes noires
				o.set_shader_parameter("fond_pupille", Vector3(0.0012, 0.0013, 0.0014))
				o.set_shader_parameter("murs_vus", 0.30)
				o.set_shader_parameter("larme", 0.05)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			c._oeil.append(o)
		else:
			var w := ShaderMaterial.new()
			w.shader = load("res://shaders/moustaches.gdshader")
			w.render_priority = DERNIER
			if bibou:
				w.set_shader_parameter("couleur", MOUSTACHES_BLANCHES)
				w.set_shader_parameter("duvet", 0.05)
			mi.material_override = w
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Entre ses pattes avant, la lumière n'entre pas : noir sur noir, rien ne se voit ; sur un poitrail
## blanc, si.
static func ombre_le_poitrail(c: Chat) -> void:
	if c.qui == "bibou":
		var p := (c._os("avantbras.L") + c._os("avantbras.R")) * 0.5
		c._robe[0].set_shader_parameter("entre_pattes", p)


## Ce que son poil (murs) et ses yeux (loin) reflètent autour de lui.
static func reflete(c: Chat, murs: Texture2D, loin: Texture2D, teinte := Vector3.ONE) -> void:
	for m in c._robe:
		m.set_shader_parameter("murs", murs)
		m.set_shader_parameter("teinte_autour", teinte)
	for m in c._oeil:
		m.set_shader_parameter("piece_autour", loin)
		m.set_shader_parameter("teinte_autour", teinte)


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
