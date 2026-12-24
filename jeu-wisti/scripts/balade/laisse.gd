class_name Laisse
extends MeshInstance3D
## La laisse : une vraie corde, qui pend, traîne un peu, et se tend quand on tire.

const N := 24
const LONGUE := 3.2  ## toute déroulée (m)
const RAYON := 0.0036
const COTES := 6
const ANNEAUX := 70

var tension := 0.0  ## 1 : tendue à fond

var _p := PackedVector3Array()
var _avant := PackedVector3Array()
var _long := 1.6
var _reste := 0.0
var _fil := PackedVector3Array()
var _cuir := ShaderMaterial.new()


func _init() -> void:
	_cuir.shader = load("res://shaders/dehors/harnais.gdshader")
	_cuir.set_shader_parameter("murs", load("res://decor/quartier/autour.hdr"))
	_cuir.set_shader_parameter("corde", true)
	_fil.resize(N + 2)
	mesh = _tube()
	material_override = _cuir
	custom_aabb = AABB(Vector3(-40, -2, -40), Vector3(80, 8, 80))


## Un tube tout droit : x va d'un bout à l'autre, y et z font le tour. L'ombreur le courbe.
func _tube() -> ArrayMesh:
	var p := PackedVector3Array()
	var uv := PackedVector2Array()
	var i := PackedInt32Array()
	for a in ANNEAUX + 1:
		for c in COTES + 1:
			var t := TAU * c / COTES
			p.append(Vector3(float(a) / ANNEAUX, cos(t), sin(t)))
			uv.append(Vector2(1.6 * a / ANNEAUX, float(c) / COTES))
			if a < ANNEAUX and c < COTES:
				var b := a * (COTES + 1) + c
				var d := b + COTES + 1
				i.append_array([b, b + 1, d, b + 1, d + 1, d])
	var t := []
	t.resize(Mesh.ARRAY_MAX)
	t[Mesh.ARRAY_VERTEX] = p
	t[Mesh.ARRAY_NORMAL] = p
	t[Mesh.ARRAY_TEX_UV] = uv
	var zero := PackedVector2Array()
	zero.resize(p.size())
	t[Mesh.ARRAY_TEX_UV2] = zero
	t[Mesh.ARRAY_INDEX] = i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
	return m


func tends(anneau: Vector3, main: Vector3) -> void:
	_p.resize(N)
	for k in N:
		_p[k] = anneau.lerp(main, k / (N - 1.0))
	_avant = _p.duplicate()


func vit(delta: float, anneau: Vector3, main: Vector3, boules: PackedVector4Array) -> void:
	if _p.is_empty() or _p[0].distance_to(anneau) > 1.5:
		tends(anneau, main)
	# elle s'enroule dans la main : jamais un tas de corde par terre
	var loin := anneau.distance_to(main)
	_long = lerpf(_long, clampf(loin * 1.10 + 0.04, 0.5, LONGUE), 1.0 - exp(-delta * 5.0))
	tension = clampf(loin / LONGUE, 0.0, 1.0)
	_reste = minf(_reste + delta, 0.05)
	while _reste >= 1.0 / 120.0:
		_reste -= 1.0 / 120.0
		_pas(1.0 / 120.0, anneau, main, boules)
	_p[0] = anneau
	_p[N - 1] = main
	_dessine()


func _pas(dt: float, anneau: Vector3, main: Vector3, boules: PackedVector4Array) -> void:
	for k in range(1, N - 1):
		var v := (_p[k] - _avant[k]) * 0.975
		_avant[k] = _p[k]
		_p[k] += v + Vector3(0, -7.0 * dt * dt, 0)
	var l := _long / (N - 1)
	for tour in 8:
		_p[0] = anneau
		_p[N - 1] = main
		for k in N - 1:
			var d := _p[k + 1] - _p[k]
			var e := d.length()
			if e < 1e-5:
				continue
			var pousse := d * (0.5 * (e - l) / e)
			_p[k] += pousse
			_p[k + 1] -= pousse
	for k in range(1, N - 1):
		_p[k].y = maxf(_p[k].y, RAYON * 1.4)
		if k > 9:
			continue
		for i in 4:  # elle glisse sur son dos, sans le traverser
			var c := Vector3(boules[i].x, boules[i].y, boules[i].z)
			var d := _p[k] - c
			var r := boules[i].w + 0.010
			if d.length_squared() < r * r:
				_p[k] = c + d.normalized() * r


func _dessine() -> void:
	for k in N:
		_fil[k + 1] = _p[k]
	_fil[0] = _p[0] * 2.0 - _p[1]
	_fil[N + 1] = _p[N - 1] * 2.0 - _p[N - 2]
	_cuir.set_shader_parameter("fil", _fil)
