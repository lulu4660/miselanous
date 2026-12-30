extends Node
## Les volumes des meubles (boites) disent-ils vrai ? Pour chacun, des points pris au hasard sur sa
## maille, à la hauteur d'un chat : de combien dépassent-ils de ses boîtes ?


func _ready() -> void:
	seed(1)
	var l := []
	var part := int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args() else -1
	var rang := 0
	for i: String in Meubles.tout():
		rang += 1
		if part >= 0 and rang % 4 != part:
			continue
		var ce := Meubles.fiche(i)
		if ce.get("pose", "sol") != "sol" or (ce.taille[1] as float) < 0.06:
			continue
		var faces := Meubles.maille(i).get_faces()
		var aires := PackedFloat32Array()
		var tout := 0.0
		for k in faces.size() / 3:
			tout += (
				(faces[3 * k + 1] - faces[3 * k]).cross(faces[3 * k + 2] - faces[3 * k]).length()
			)
			aires.append(tout)
		var boites: Array = ce.get("boites", [])
		var hors := 0
		var vus := 0
		var pire := 0.0
		var ou := Vector3.ZERO
		for n in 500:
			var k := aires.bsearch(randf() * tout)
			if k >= aires.size():
				continue
			var u := randf()
			var v := randf()
			if u + v > 1.0:
				u = 1.0 - u
				v = 1.0 - v
			var p := faces[3 * k] * (1.0 - u - v) + faces[3 * k + 1] * u + faces[3 * k + 2] * v
			if p.y > 0.46 or p.y < 0.03:
				continue
			vus += 1
			var d := INF
			for w: Array in Meubles.volumes(i):
				var q := (p - Vector3(w[0], w[1], w[2])).abs() - Vector3(w[3], w[4], w[5])
				d = minf(d, q.max(Vector3.ZERO).length())
			for b: Dictionary in boites:
				var q := (p - Vector3(b.b[0], b.b[1], b.b[2])).rotated(
					Vector3.UP, -deg_to_rad(b.b[6])
				)
				q = q.abs() - Vector3(b.b[3], b.b[4], b.b[5])
				d = minf(d, q.max(Vector3.ZERO).length())
			if boites.is_empty():
				d = 0.0
			if d > 0.04:
				hors += 1
			if d > pire:
				pire = d
				ou = p
		if vus > 12 and hors > 0.03 * vus:
			l.append(
				[
					hors * 100.0 / vus,
					(
						"%s (%s) : %d %% hors, au pire %.0f cm en %.2v"
						% [i, ce.rayon, hors * 100 / vus, pire * 100.0, ou]
					)
				]
			)
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for x: Array in l:
		print("DIT ", x[1])
	print("DIT %d meubles à revoir" % l.size())
	get_tree().quit()
