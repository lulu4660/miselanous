class_name Reflet
extends MeshInstance3D
## La tache de soleil d'un petit miroir : elle glisse partout où va ton doigt, sur le tapis, les
## meubles et les murs. Il la voit, il la veut, il ne l'aura jamais.

const LARGE := 0.21
const LOIN := 6.0
const DEVANT := 0.62

var ou := Vector3(0.1, 0.0, 0.42)  ## où elle est
var dessus := Vector3.UP  ## vers où regarde ce qu'elle éclaire
var force := 0.0

var _de := Vector3.INF  ## le rayon du doigt, un peu en retard : la main n'est jamais raide
var _dir := Vector3.ZERO
var _vers := Vector3.ZERO
var _t := 0.0


func _init() -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * LARGE
	mesh = q
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/reflet.gdshader")
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sorting_offset = 2.0


## Le premier mur, meuble ou sol que rencontre un rayon : [où, vers où il regarde], ou [].
static func trace(de: Vector3, dir: Vector3) -> Array:
	const LARGEUR := 0.40
	var l := 0.0
	for i in 48:
		var p := de + dir * l
		var sol := p.y
		var libre := minf(sol, LARGEUR)
		var o := Relief.obstacle(p, LARGEUR)
		if o.w > 0.0:
			libre = minf(libre, LARGEUR - o.w)
		if libre < 0.004:
			var n := Vector3.UP if sol < 0.006 else Vector3(o.x, o.y, o.z)
			return [p, n]
		# une boule n'est qu'une approximation : on avance prudemment
		l += maxf(libre * (0.85 if o.w <= 0.0 else 0.6), 0.003)
		if l > LOIN:
			break
	return []


func vise(de: Vector3, dir: Vector3) -> void:
	if not _de.is_finite():
		_dir = dir
	_de = de
	_vers = dir


func maj(dt: float, tenu: bool) -> void:
	_t += dt
	force = move_toward(force, 1.0 if tenu else 0.72, dt * 3.0)
	if _de.is_finite():
		_dir = _dir.lerp(_vers, 1.0 - exp(-dt * 20.0)).normalized()
		var tremble := Vector3(sin(_t * 7.3) + sin(_t * 12.1), sin(_t * 8.9), 0.0) * 0.0012
		var r := trace(_de, (_dir + tremble).normalized())
		if not r.is_empty():
			ou = r[0]
			dessus = r[1]
			# elle reste dans la pièce : sinon, il la suivrait jusque derrière toi
			ou = Vector3(clampf(ou.x, -2.2, 2.2), ou.y, minf(ou.z, DEVANT))
	var cote := Vector3.RIGHT if absf(dessus.x) < 0.9 else Vector3.BACK
	var z := dessus
	var x := cote.cross(z).cross(z).normalized() * -1.0
	basis = Basis(x, z.cross(x), z)
	position = ou + dessus * 0.012
	material_override.set_shader_parameter("force", force)
