class_name Croissance
extends RefCounted
## Ils arrivent petits, et ils grandissent un peu chaque jour. Un jour pour toi, une semaine pour
## eux : Wisti est adulte au bout de quarante jours environ.
##
## Le corps d'un chaton n'est pas celui d'un adulte en plus petit : sa tête et ses oreilles sont
## grandes, son museau court, son cou et ses pattes minces (atelier/14_chaton.py).

const ADULTE := 12.0  ## mois
const ARRIVEE := {"wisti": 3.0, "bibou": 6.0}  ## leur âge quand on les adopte (mois)
const PAR_JOUR := 7.0 / 30.4  ## de combien ils vieillissent chaque jour (mois)

## Par âge (mois) : sa taille, celle de sa tête, de ses oreilles, la part de chaton dans sa forme,
## la hauteur de sa voix, la longueur de son cou et celle de sa queue.
const AGES := [
	[2.0, 0.55, 1.42, 1.00, 1.12, 1.62, 0.76, 0.78],
	[3.0, 0.63, 1.34, 1.08, 1.00, 1.50, 0.80, 0.82],
	[4.0, 0.70, 1.27, 1.14, 0.85, 1.38, 0.85, 0.87],
	[5.0, 0.765, 1.20, 1.16, 0.68, 1.28, 0.90, 0.92],
	[6.0, 0.82, 1.14, 1.15, 0.52, 1.20, 0.94, 0.96],
	[8.0, 0.90, 1.065, 1.09, 0.26, 1.09, 0.98, 1.0],
	[10.0, 0.96, 1.02, 1.03, 0.08, 1.03, 1.0, 1.0],
	[12.0, 1.0, 1.0, 1.0, 0.0, 1.0, 1.0, 1.0],
]

static var forces := {}  ## pour les essais : l'âge qu'on veut leur voir


## Tout ce qui change avec son âge, à cet âge-là : une ligne d'AGES.
static func a_cet_age(mois: float) -> PackedFloat32Array:
	var r := PackedFloat32Array(AGES[-1])
	for i in range(AGES.size() - 1, 0, -1):
		var a: Array = AGES[i - 1]
		var b: Array = AGES[i]
		if mois < b[0]:
			var x := clampf((mois - a[0]) / (b[0] - a[0]), 0.0, 1.0)
			for k in r.size():
				r[k] = lerpf(a[k], b[k], x)
	return r


## Lui donne le corps de cet âge, là où il est.
static func grandit(c: Chat, mois: float) -> void:
	var g := a_cet_age(mois)
	c.mois = mois
	c.taille = g[1]
	c.tete = g[2]
	c.voix = g[5]
	c.scale = Vector3.ONE * g[1]
	var s := c.squelette
	s.set_bone_pose_scale(s.find_bone("tete"), Vector3.ONE * g[2])
	for o: String in ["oreille.L", "oreille.R"]:
		s.set_bone_pose_scale(s.find_bone(o), Vector3.ONE * g[3])
	for mi: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
		var k := mi.find_blend_shape_by_name("chaton")
		if k >= 0:
			mi.set_blend_shape_value(k, g[4])
	for m in c._robe:
		m.set_shader_parameter("taille", g[1])
	c.allure.corps.proportions(g[2], g[6], g[7])
	c._bouche.rapetisse(g[4])
	c.allure.taille = g[1]


## Celui de ses portraits qui lui ressemble : tout petit, à moitié grand, ou adulte.
static func portrait(mois: float) -> String:
	return "_petit" if mois < 5.0 else "_moyen" if mois < 9.0 else ""


## Ce qu'on dit quand il prend un mois.
static func fete(nom: String, mois: float) -> String:
	if mois >= ADULTE:
		return "%s a un an ! Le voilà grand, maintenant." % nom
	return "%s a %d mois aujourd'hui !\nIl a encore grandi." % [nom, int(mois + 0.001)]


## « 3 mois et 2 semaines », « 1 an ».
static func dit(mois: float) -> String:
	if mois >= ADULTE:
		var ans := int(mois / 12.0)
		return "%d an%s" % [ans, "s" if ans > 1 else ""]
	var m := int(mois + 0.001)
	var semaines := int((mois + 0.001 - m) * 30.4 / 7.0)
	if semaines == 0:
		return "%d mois" % m
	return "%d mois et %d semaine%s" % [m, semaines, "s" if semaines > 1 else ""]
