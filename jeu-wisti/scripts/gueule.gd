class_name Gueule
extends BoneAttachment3D
## L'intérieur de sa bouche : une langue souple et quatre canines, cachées quand elle est fermée.

const CHARNIERE := Vector3(0, 0.356, 0.328)  ## la mâchoire, comme dans atelier/bouche.py
const ANGLE := 24.0
const RACINE := Vector3(0, 0.3452, 0.3690)
const LONGUEUR := 0.031

var _langue: MeshInstance3D
var _matiere: ShaderMaterial
var _machoire: Node3D
var _fixe: Node3D
var _crocs: Array[Node3D] = []
var _tete := Transform3D()


func _init(s: Skeleton3D) -> void:
	bone_name = "tete"
	_fixe = Node3D.new()
	_tete = s.get_bone_global_rest(s.find_bone("tete")).affine_inverse()
	_fixe.transform = _tete
	add_child(_fixe)
	_machoire = Node3D.new()
	_machoire.position = CHARNIERE
	_fixe.add_child(_machoire)
	_matiere = ShaderMaterial.new()
	_matiere.shader = load("res://shaders/langue.gdshader")
	_langue = MeshInstance3D.new()
	_langue.mesh = _ruban()
	_langue.material_override = _matiere
	_langue.position = RACINE - CHARNIERE
	_langue.custom_aabb = AABB(Vector3(-0.05, -0.08, -0.05), Vector3(0.1, 0.16, 0.16))
	_machoire.add_child(_langue)
	var ivoire := StandardMaterial3D.new()
	ivoire.albedo_color = Color(0.86, 0.82, 0.72)
	ivoire.roughness = 0.35
	for c: float in [1.0, -1.0]:
		_dent(_fixe, Vector3(0.0118 * c, 0.3478, 0.3985), 0.0125, -1.0, ivoire)
		_dent(_machoire, Vector3(0.0092 * c, 0.3405, 0.3995) - CHARNIERE, 0.0070, 1.0, ivoire)
	regle(0.0, 0.0, 0.0)


## Un chaton a le museau plus court et plus étroit (atelier/14_chaton.py, visage). 1 : trois mois.
func rapetisse(chaton: float) -> void:
	var grand := Vector3.ONE - Vector3(0.13, 0.12, 0.28) * chaton
	var de := Vector3(0, 0.374, 0.376)
	_fixe.transform = _tete * Transform3D(Basis.from_scale(grand), de - de * grand)


func _dent(ou: Node3D, pos: Vector3, haut: float, sens: float, m: Material) -> void:
	var c := CylinderMesh.new()
	c.top_radius = 0.0003
	c.bottom_radius = 0.0018
	c.height = haut
	c.radial_segments = 8
	c.rings = 1
	var d := MeshInstance3D.new()
	d.mesh = c
	d.material_override = m
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	d.position = Vector3(0, sens * haut * 0.5, 0)
	d.rotation.x = 0.0 if sens > 0.0 else PI
	var racine := Node3D.new()  # elle sort de la gencive à mesure que la lèvre se soulève
	racine.position = pos
	racine.add_child(d)
	ou.add_child(racine)
	_crocs.append(racine)


## Une bande : UV.x en travers (-1 à 1), UV.y de la racine au bout ; le shader lui donne sa forme.
func _ruban() -> ArrayMesh:
	var p := PackedVector3Array()
	var uv := PackedVector2Array()
	var tri := PackedInt32Array()
	for j in 17:
		for i in 9:
			p.append(Vector3(i / 4.0 - 1.0, 0, j / 16.0))
			uv.append(Vector2(i / 4.0 - 1.0, j / 16.0))
	for j in 16:
		for i in 8:
			var a := j * 9 + i
			tri.append_array([a, a + 1, a + 9, a + 1, a + 10, a + 9])
	var t := []
	t.resize(Mesh.ARRAY_MAX)
	t[Mesh.ARRAY_VERTEX] = p
	t[Mesh.ARRAY_TEX_UV] = uv
	t[Mesh.ARRAY_INDEX] = tri
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
	return m


func regle(ouverte: float, sortie: float, courbe: float) -> void:
	visible = ouverte > 0.03
	if not visible:
		return
	_machoire.rotation.x = deg_to_rad(ANGLE * ouverte)
	for i in _crocs.size():
		var bas := i % 2 == 1  # entrouverte, ses lèvres cachent encore ses crocs, surtout ceux du bas
		var sort := smoothstep(0.35, 0.80, ouverte) if bas else lerpf(0.55, 1.0, ouverte)
		_crocs[i].scale = Vector3(1.0, maxf(sort, 0.02), 1.0)
		_crocs[i].visible = sort > 0.02
	_langue.position = RACINE - CHARNIERE + Vector3(0, 0.0045 * maxf(ouverte - 0.6, 0.0), 0)
	_matiere.set_shader_parameter("longueur", LONGUEUR * (1.0 + 1.15 * sortie))
	# rentrée, elle repose au fond ; sortie, elle passe par-dessus les dents du bas
	_matiere.set_shader_parameter("depart", 0.30 - 0.04 * sortie)
	_matiere.set_shader_parameter("courbe", lerpf(-0.55, courbe, smoothstep(0.0, 0.5, sortie)))
	_matiere.set_shader_parameter("sortie", sortie)
