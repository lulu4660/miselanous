class_name Rideaux
extends Node3D
## Les rideaux d'une fenêtre : une tringle, deux pans qui respirent, ou un store. L'air les remue,
## la lumière les traverse, et un chat peut y planter ses griffes.

## prix, puis : coupe (long jusqu'au sol, court, store), plis, ce qui traverse, ce que la fenêtre
## perd de lumière.
const MODELES := {
	lin = {nom = "Rideaux de lin", prix = 80, coupe = "long", plis = 7, voit = 0.42, laisse = 0.94},
	voile =
	{
		nom = "Voilages",
		prix = 70,
		coupe = "long",
		plis = 11,
		voit = 0.75,
		laisse = 0.88,
		large = 0.62
	},
	velours =
	{nom = "Rideaux de velours", prix = 160, coupe = "long", plis = 5, voit = 0.10, laisse = 0.88},
	court =
	{nom = "Petits rideaux", prix = 50, coupe = "court", plis = 7, voit = 0.42, laisse = 0.94},
	store =
	{nom = "Store en tissu", prix = 65, coupe = "store", plis = 4, voit = 0.35, laisse = 0.68},
}
const COULEURS := [
	["#F3E8D2", "#8A5A3A"],
	["#E9B49C", "#8A5A3A"],
	["#A9C9BE", "#C9A15B"],
	["#E5B650", "#5E4636"],
	["#C4607A", "#C9A15B"],
	["#3F5C86", "#C9A15B"],
	["#7E9A6A", "#8A5A3A"],
	["#F6F3EC", "#C9C2B4"],
	["#A2503C", "#C9A15B"],
	["#5E4A70", "#C9A15B"]
]
const C := 40  ## colonnes et rangées d'un pan
const L := 14

var mur := 0
var trou: Dictionary
var pans: Array[ShaderMaterial] = []


static func laisse(t: Dictionary) -> float:
	return MODELES[t.r.i].laisse if t.has("r") else 1.0


static func fiche(quoi: String) -> Dictionary:
	var ce: Dictionary = MODELES[quoi].duplicate()
	ce.couleurs = COULEURS
	return ce


func _init(salle: Salle, k: int, t: Dictionary) -> void:
	mur = k
	trou = t
	var r: Dictionary = t.r
	var ce: Dictionary = MODELES[r.i]
	var f := Meubles.fiche(t.i)
	var bas: float = t.get("bas", f.bas)
	var haut: float = minf(bas + f.haut + 0.14, salle.haut - 0.05)
	var c := Meubles.couleurs({couleurs = COULEURS}, r.get("c", 0))
	position = salle.sur_le_mur(k, t.u, 0.0)
	rotation.y = Salle.TOURS[k]
	var demi: float = f.large * 0.5 + 0.16
	var tissu := _tissu(c[0], ce.voit)
	if ce.coupe == "store":
		_pan(_store(f.large + 0.10, haut, bas + f.haut * 0.62, ce.plis), tissu)
		return
	var fin := 0.02 if ce.coupe == "long" else maxf(bas - 0.16, 0.02)
	var large: float = ce.get("large", 0.40) * (0.55 + 0.45 * f.large / 1.4)
	large = minf(large, demi * 0.98)
	for s: float in [-1.0, 1.0]:
		_pan(_voile(s, demi, large, haut, fin, ce.plis), tissu)
	_tringle(demi + 0.10, haut + 0.012, c[1])


func _tissu(c: Color, voit: float) -> ShaderMaterial:
	var m := Salle.ombreur("rideau")
	var l := c.srgb_to_linear()
	m.set_shader_parameter("teinte", Vector3(l.r, l.g, l.b))
	m.set_shader_parameter("matieres", load("res://maison/reel/meubles.webp"))
	m.set_shader_parameter("voit", voit)
	m.render_priority = 0
	pans.append(m)
	return m


func _pan(maille: Mesh, m: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = maille
	mi.material_override = m
	mi.extra_cull_margin = 0.15
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## f(u, v) donne un point du tissu ; u et v de 0 à 1.
func _grille(f: Callable) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for j in L + 1:
		for i in C + 1:
			var uv := Vector2(float(i) / C, float(j) / L)
			var p: Vector3 = f.call(uv.x, uv.y)
			st.set_uv(uv)
			st.set_color(Color(uv.y, 0, 0))
			st.add_vertex(p)
	for j in L:
		for i in C:
			var a := j * (C + 1) + i
			for q: int in [a, a + 1, a + C + 2, a, a + C + 2, a + C + 1]:
				st.add_index(q)
	st.generate_normals()
	return st.commit()


## Un pan qui pend : serré en haut, il s'ouvre un peu vers le bas, et ses plis changent de l'un à
## l'autre.
func _voile(s: float, demi: float, large: float, haut: float, bas: float, plis: int) -> ArrayMesh:
	return _grille(
		func(u: float, v: float) -> Vector3:
			var a := u * plis * TAU
			var creux := 0.024 + 0.012 * v
			var x := u * large * (0.90 + 0.10 * v) + 0.010 * sin(a * 0.5 + v * 2.0)
			var z := creux * (sin(a) + 0.35 * sin(a * 0.53 + 1.3 + v * 1.7))
			return Vector3(s * (demi - x), lerpf(haut, bas, v), 0.075 + z)
	)


## Un store : bien tendu en haut, ses plis s'empilent en bas.
func _store(large: float, haut: float, bas: float, plis: int) -> ArrayMesh:
	return _grille(
		func(u: float, v: float) -> Vector3:
			var pli := absf(sin(v * plis * PI)) * 0.030 * smoothstep(0.0, 0.5, v)
			var y := lerpf(haut, bas, v) - pli * 0.5 - 0.012 * sin(u * PI) * v
			return Vector3((u - 0.5) * large, y, 0.035 + pli)
	)


func _tringle(demi: float, y: float, c: Color) -> void:
	var m := Salle.ombreur("meuble")
	var l := c.srgb_to_linear()
	var z := PackedVector4Array()
	var f := PackedVector4Array()
	z.resize(8)
	f.resize(8)
	z.fill(Vector4(l.r, l.g, l.b, 6))
	f.fill(Vector4(0.4, 0, 0, 0))
	m.set_shader_parameter("zones", z)
	m.set_shader_parameter("finis", f)
	m.set_shader_parameter("matieres", load("res://maison/reel/meubles.webp"))
	var barre := CylinderMesh.new()
	barre.top_radius = 0.012
	barre.bottom_radius = 0.012
	barre.height = demi * 2.0
	barre.radial_segments = 10
	barre.rings = 1
	var boule := SphereMesh.new()
	boule.radius = 0.026
	boule.height = 0.052
	boule.radial_segments = 14
	boule.rings = 7
	for q: Array in [[barre, 0.0], [boule, -demi], [boule, demi]]:
		var mi := MeshInstance3D.new()
		mi.mesh = _colore(q[0])
		mi.material_override = m
		mi.position = Vector3(q[1], y, 0.075)
		if q[0] == barre:
			mi.rotation.z = PI / 2.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


## Les formes toutes faites n'ont pas de couleurs : celles-ci disent zone 0, rien dans l'ombre.
static func _colore(m: PrimitiveMesh) -> ArrayMesh:
	var t := m.get_mesh_arrays()
	var c := PackedColorArray()
	c.resize((t[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	c.fill(Color(1.0 / 16.0, 1, 0))
	t[Mesh.ARRAY_COLOR] = c
	var a := ArrayMesh.new()
	a.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
	return a


## Ses griffes sont plantées là (dans la pièce) : les plis y convergent.
func tire(ou: Vector3, force: float) -> void:
	var p := to_local(ou)
	for m in pans:
		m.set_shader_parameter("tire", Vector4(p.x, p.y, p.z, force))
