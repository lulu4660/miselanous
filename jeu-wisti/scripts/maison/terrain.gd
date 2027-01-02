class_name Terrain
extends Node3D
## La pelouse vue de près : des brins d'herbe un par un, toujours les mêmes, qui suivent la vue
## (shaders/maison/gazon.gdshader) ; et la carte du sol, vue de dessus : où l'herbe pousse, où la
## pluie laisse des flaques.

const PAS := 0.05  ## un point de la carte (m)
## Les deux carrés de brins : combien de touffes, de brins chacune, le côté (m), pliés ou non.
const CARRES := [[1300, 9, 2.1, true], [1900, 11, 4.8, false]]
const EN_BALADE := 0.34  ## la part de ces touffes qu'on garde en promenade, où il y a tant d'autres choses
const FLAQUES := 7
const TOUFFE := 0.045  ## (m)

var flaques: Array[Vector3] = []  ## x, z, rayon ; pour les pattes des chats

var _herbes: Array[MultiMeshInstance3D] = []
var _m: Array[ShaderMaterial] = []
var _carte: ImageTexture


## matiere : la sienne, en balade (le même pré, sous la lumière du quartier).
func _init(matiere: ShaderMaterial = null) -> void:
	name = "Terrain"
	for c: Array in CARRES:
		var m: ShaderMaterial = matiere.duplicate() if matiere else Salle.ombreur("gazon")
		m.set_shader_parameter("cote", c[2])
		m.set_shader_parameter("large", 0.0015 if c[3] else 0.0022)
		m.render_priority = Robe.DERNIER
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _touffe(c[1], c[3])
		mm.instance_count = int(c[0] * (EN_BALADE if matiere else 1.0))
		var g := RandomNumberGenerator.new()
		g.seed = 11 + c[1]
		for i in mm.instance_count:
			mm.set_instance_transform(i, Transform3D.IDENTITY)
			mm.set_instance_custom_data(i, Color(g.randf(), g.randf(), g.randf(), g.randf()))
		mm.custom_aabb = AABB(Vector3(-40, -1, -40), Vector3(80, 3, 80))
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		_herbes.append(n)
		_m.append(m)


## Une poignée de brins : pliés (deux étages), ou d'un seul trait.
static func _touffe(combien: int, plie: bool) -> ArrayMesh:
	var g := RandomNumberGenerator.new()
	g.seed = 3
	var p := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var i := PackedInt32Array()
	for k in combien:
		var ou := Vector2.from_angle(g.randf() * TAU) * sqrt(g.randf()) * TOUFFE
		var lui := Vector2(g.randf(), g.randf())
		var b := p.size()
		for e: float in [0.0, 0.52] if plie else [0.0]:
			for x: float in [-1.0, 1.0]:
				p.append(Vector3(ou.x, 0, ou.y))
				uv.append(Vector2(x, e))
				uv2.append(lui)
		p.append(Vector3(ou.x, 0, ou.y))
		uv.append(Vector2(0, 1))
		uv2.append(lui)
		if plie:
			i.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2, b + 2, b + 3, b + 4])
		else:
			i.append_array([b, b + 1, b + 2])
	var t := []
	t.resize(Mesh.ARRAY_MAX)
	t[Mesh.ARRAY_VERTEX] = p
	t[Mesh.ARRAY_TEX_UV] = uv
	t[Mesh.ARRAY_TEX_UV2] = uv2
	t[Mesh.ARRAY_INDEX] = i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
	return m


## herbe : pousse-t-elle sur ce sol, et jusqu'où ; gene : ce qui l'empêche (voir Jardin._gene).
func seme(r: Rect2, herbe: Dictionary, couleurs: Array, gene: Array) -> void:
	for n in _herbes:
		n.visible = not herbe.is_empty()
	for m in _m:
		m.set_shader_parameter("couleurs", PackedColorArray(couleurs))
		m.set_shader_parameter("hauteur", clampf(herbe.get("h", 0.0) * 0.95, 0.05, 0.085))
	var l := ceili(r.size.x / PAS)
	var h := ceili(r.size.y / PAS)
	var rouge := PackedByteArray()
	rouge.resize(l * h)
	rouge.fill(0 if herbe.is_empty() else 255)
	for q: Array in gene:
		_efface(rouge, l, h, r.position, q)
	_creuse(r, gene)
	var tout := PackedByteArray()
	tout.resize(l * h * 2)
	for i in l * h:
		tout[i * 2] = rouge[i]
	for f in flaques:
		_remplit(tout, l, h, r.position, f)
	var im := Image.create_from_data(l, h, false, Image.FORMAT_RG8, tout)
	_carte = ImageTexture.create_from_image(im)
	RenderingServer.global_shader_parameter_set("terrain_ici", _carte)
	RenderingServer.global_shader_parameter_set(
		"terrain_cadre", Vector4(r.position.x, r.position.y, 1.0 / (l * PAS), 1.0 / (h * PAS))
	)


## Rangée par rangée, ce que couvre un rectangle tourné ou un rond.
static func _efface(t: PackedByteArray, l: int, h: int, coin: Vector2, q: Array) -> void:
	var loin: float = q[1].length()
	var c := cos(q[2])
	var s := sin(q[2])
	var d: Vector2 = q[1]
	for j in range(maxi(int((q[0].y - loin - coin.y) / PAS), 0), h):
		var y: float = coin.y + (j + 0.5) * PAS - q[0].y
		if y > loin:
			break
		var a := -loin
		var b := loin
		if q[3]:
			if absf(y) >= d.x:
				continue
			b = sqrt(d.x * d.x - y * y)
			a = -b
		else:  # |x c - y s| < d.x et |x s + y c| < d.y
			for e: Array in [[c, y * s, d.x], [s, -y * c, d.y]]:
				if absf(e[0]) < 0.0001:
					if absf(e[1]) >= e[2]:
						b = a
					continue
				var u: float = (e[1] - e[2]) / e[0]
				var v: float = (e[1] + e[2]) / e[0]
				a = maxf(a, minf(u, v))
				b = minf(b, maxf(u, v))
		var de := clampi(roundi((q[0].x + a - coin.x) / PAS), 0, l)
		for i in range(de, clampi(roundi((q[0].x + b - coin.x) / PAS), 0, l)):
			t[j * l + i] = 0


## Là où l'eau reste : loin des meubles, et jamais deux flaques l'une sur l'autre.
func _creuse(r: Rect2, gene: Array) -> void:
	flaques.clear()
	var g := RandomNumberGenerator.new()
	g.seed = 29
	for essai in 260:
		if flaques.size() >= FLAQUES:
			break
		var rayon := g.randf_range(0.24, 0.52)
		var p := Vector2(
			g.randf_range(r.position.x + rayon, r.end.x - rayon),
			g.randf_range(r.position.y + rayon, r.end.y - rayon)
		)
		if flaques.any(
			func(f: Vector3) -> bool: return Vector2(f.x, f.y).distance_to(p) < f.z + rayon + 0.5
		):
			continue
		if gene.any(
			func(q: Array) -> bool:
				return not q[4] and p.distance_to(q[0]) < rayon * 0.7 + minf(q[1].x, q[1].y)
		):
			continue
		flaques.append(Vector3(p.x, p.y, rayon))


static func _remplit(t: PackedByteArray, l: int, h: int, coin: Vector2, f: Vector3) -> void:
	var loin := f.z * 1.25
	for j in range(
		maxi(int((f.y - loin - coin.y) / PAS), 0), mini(int((f.y + loin - coin.y) / PAS) + 1, h)
	):
		for i in range(
			maxi(int((f.x - loin - coin.x) / PAS), 0), mini(int((f.x + loin - coin.x) / PAS) + 1, l)
		):
			var d := Vector2(
				coin.x + (i + 0.5) * PAS - f.x, (coin.y + (j + 0.5) * PAS - f.y) * 1.25
			)
			var k := clampf(1.0 - d.length() / loin, 0.0, 1.0)
			var v := int(255.0 * smoothstep(0.0, 0.75, k))
			t[(j * l + i) * 2 + 1] = maxi(t[(j * l + i) * 2 + 1], v)
