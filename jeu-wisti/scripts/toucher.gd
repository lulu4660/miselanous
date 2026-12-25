class_name Toucher
extends RefCounted
## Le corps de Wisti en formes simples, pour savoir où le doigt se pose.

const PATTE := Vector3(0, -0.006, 0.020)  ## du bout de l'os au milieu du coussinet


## Cherche où le doigt touche Wisti. Renvoie {} ou {zone, point}.
static func touche(chat: Chat, origine: Vector3, dir: Vector3) -> Dictionary:
	# sa tête telle qu'on la voit : tournée vers ce qu'il regarde
	var br := chat.vivant.tete_monde
	var nuque := chat.vivant.tete_ou if chat.vivant.tete_ou.is_finite() else chat._os("tete")
	var crane := nuque + br * Vector3(0, 0.012, 0.055)
	var museau := nuque + br * Vector3(0, -0.035, 0.125)
	# la colonne passe au ras du dos : le milieu du corps est 5 cm plus bas
	var ventre := chat._pres("dos2", Vector3(0, -0.048, 0))
	var hanches := chat._pres("bassin", Vector3(0, -0.048, 0))
	var formes := [
		["tete", crane, crane + br * Vector3(0, 0.03, 0), 0.068],
		["menton", museau, museau + br * Vector3(0, -0.01, -0.05), 0.036],
		["oreille", crane, crane + br * Vector3(0.062, 0.085, -0.02), 0.026],
		["oreille", crane, crane + br * Vector3(-0.062, 0.085, -0.02), 0.026],
		["cou", chat._os("cou1"), nuque, 0.070],
		[
			"cou",
			chat._pres("cou1", Vector3(0, -0.075, 0.03)),
			chat._pres("tete", Vector3(0, -0.02, 0.02)),
			0.062
		],
		["corps", ventre, chat._pres("cou1", Vector3(0, -0.055, 0)), 0.092],
		["corps", hanches, ventre, 0.094],
		["corps", hanches, chat._pres("queue1", Vector3(0, -0.03, 0)), 0.070],
	]
	# elle se courbe : os par os, jusqu'à la pointe
	var queue := PackedVector3Array()
	for n in ["queue1", "queue3", "queue5", "queue6", "queue7"]:
		queue.append(chat._os(n))
	queue.append(queue[4] * 2.0 - queue[3])
	for i in 5:
		formes.append(["queue", queue[i], queue[i + 1], 0.027])
	for c in ["L", "R"]:
		formes.append(["corps", chat._os("epaule." + c), chat._os("avantbras." + c), 0.045])
		formes.append(["patte", chat._os("avantbras." + c), chat._os("doigts." + c), 0.030])
		formes.append(["patte", chat._os("jambe." + c), chat._os("meta." + c), 0.040])
		formes.append(["patte", chat._os("meta." + c), chat._os("pied." + c), 0.028])
		formes.append(["patte", chat._os("cuisse." + c), chat._os("jambe." + c), 0.060])
	var meilleur := {}
	var prof := 1e9
	for f in formes:
		var pts := Geometry3D.get_closest_points_between_segments(
			origine, origine + dir * 6.0, f[1], f[2]
		)
		var ecart: float = pts[0].distance_to(pts[1])
		if ecart < f[3]:
			var t: float = (pts[0] - origine).dot(dir) - sqrt(f[3] * f[3] - ecart * ecart)
			if t < prof:
				prof = t
				meilleur = {zone = f[0], point = origine + dir * t}
	if meilleur and meilleur.zone == "corps" and chat.etat == "ventre":
		meilleur.zone = "ventre"
	return meilleur


## Son corps en quelques boules (centre, rayon), pour l'ombre douce au sol.
static func boules(chat: Chat) -> PackedVector4Array:
	var b := PackedVector4Array()
	for o in [["bassin", 0.088], ["dos2", 0.092], ["cou1", 0.078], ["tete", 0.055]]:
		var p := chat._pres(o[0], Vector3(0, 0 if o[0] == "tete" else -0.045, 0))
		b.append(Vector4(p.x, p.y, p.z, o[1]))
	var q := chat._os("queue5")
	b.append(Vector4(q.x, q.y, q.z, 0.022))
	return b


## Le bas de ses quatre pattes, du pied au coude ou au jarret, sa queue, ses poignets :
## pour leur reflet et leur ombre de contact.
static func pattes(chat: Chat) -> PackedVector3Array:
	var b := PackedVector3Array()
	for o in ["doigts.L", "doigts.R", "pied.L", "pied.R"]:
		b.append(chat._pres(o, PATTE))
	for o in [
		"avantbras.L",
		"avantbras.R",
		"meta.L",
		"meta.R",
		"queue3",
		"queue5",
		"queue7",
		"main.L",
		"main.R"
	]:
		b.append(chat._os(o))
	return b


## La boule qui contient tout ça : plus loin, le sol n'a ni son ombre ni son reflet à calculer.
static func autour(corps: PackedVector4Array, bouts: PackedVector3Array) -> Vector4:
	var boite := AABB(bouts[0], Vector3.ZERO)
	for p in bouts:
		boite = boite.expand(p)
	for b in corps:
		boite = boite.merge(AABB(Vector3(b.x, b.y, b.z), Vector3.ZERO).grow(b.w))
	var c := boite.get_center()
	return Vector4(c.x, c.y, c.z, boite.size.length() * 0.5)
