extends Node
## La laisse et sa vraie peau, relevées pendant une balade, pour mesurer si l'une entre dans l'autre
## (atelier/quartier/traverse.py). Arguments : dossier, puis une scène : marche, mene ou pauses.
## À lancer avec --headless --fixed-fps 60.

const POSES := [
	"assis",
	"patte",
	"couche",
	"ventre",
	"couche",
	"etire",
	"renifle",
	"toilette",
	"campe",
	"tapi",
	"mange",
	"pain"
]

var salon: Node3D
var chat: Chat
var p: Promenade
var _n := 0
var _k := 0
var _dossier := ""
var _chaque := 20  ## images entre deux relevés (troisième argument)


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	_dossier = a[0]
	if a.size() > 2:
		_chaque = int(a[2])
	Partie.efface()
	seed(5)
	Foyer.depart = Foyer.salon_d_avant()
	salon = load("res://salon.tscn").instantiate()
	add_child(salon)
	chat = salon.chat
	chat._attendu = false
	salon.ui._mots.passe_tout()
	var t := Trajet.new()
	for k: int in [1, 4, 6, 7]:
		t.vers(PlanQuartier.CROISEMENTS[k])
	salon.part_en_balade(t.complet(), Rencontres.tire())
	while salon.promenade == null or salon.ui.rideau.ferme:
		await get_tree().process_frame
	p = salon.promenade
	p.rencontres.liste.clear()
	chat.vivant.modification_processed.connect(_releve)
	await call("_" + a[1])
	print("relevés : ", _k)
	get_tree().quit()


func _attend(s: float) -> void:
	for i in int(s * 60.0):
		await get_tree().process_frame


func _marche() -> void:
	await _attend(24.0)


## Le doigt tourne autour de lui, plus ou moins loin : il se retourne, passe sous la laisse.
func _mene() -> void:
	var ou := func(x: float, y: float, bas: bool) -> void:
		var e := InputEventScreenTouch.new()
		e.position = salon.ui.depuis_piece(Vector2(x, y) * salon.ui.cadre.size)
		e.pressed = bas
		p.geste(e)
	for q: Vector2 in [
		Vector2(0.8, 0.5),
		Vector2(0.2, 0.5),
		Vector2(0.5, 0.95),
		Vector2(0.9, 0.8),
		Vector2(0.5, 0.2)
	]:
		ou.call(q.x, q.y, true)
		await _attend(3.4)
		ou.call(q.x, q.y, false)
		await _attend(0.4)


func _pauses() -> void:
	var plan: Array[Dictionary] = []
	for nom: String in POSES:
		plan.append(Envies.pose(nom, 0.7, 1.3))
	p.fait(plan, 1.2)
	await _attend(24.0)


## La peau au repos, ses os et ses formes : une seule fois.
func _peau() -> void:
	var m := chat._maille
	var a := m.mesh.surface_get_arrays(0)
	var par: int = a[Mesh.ARRAY_BONES].size() / a[Mesh.ARRAY_VERTEX].size()
	var f := FileAccess.open(_dossier + "/peau.bin", FileAccess.WRITE)
	var formes := (m.mesh as ArrayMesh).surface_get_blend_shape_arrays(0)
	for n in [a[Mesh.ARRAY_VERTEX].size(), par, m.skin.get_bind_count(), formes.size()]:
		f.store_32(n)
	f.store_buffer(a[Mesh.ARRAY_VERTEX].to_byte_array())
	f.store_buffer(a[Mesh.ARRAY_NORMAL].to_byte_array())
	f.store_buffer(PackedInt32Array(a[Mesh.ARRAY_BONES]).to_byte_array())
	f.store_buffer(PackedFloat32Array(a[Mesh.ARRAY_WEIGHTS]).to_byte_array())
	for q: Array in formes:
		f.store_buffer(q[Mesh.ARRAY_VERTEX].to_byte_array())
	f.close()
	f = FileAccess.open(_dossier + "/faces.bin", FileAccess.WRITE)
	f.store_buffer((a[Mesh.ARRAY_INDEX] as PackedInt32Array).to_byte_array())
	f.close()
	f = FileAccess.open(_dossier + "/os.txt", FileAccess.WRITE)
	for i in m.skin.get_bind_count():
		var os := chat.squelette.find_bone(m.skin.get_bind_name(i))
		if os < 0:
			os = m.skin.get_bind_bone(i)
		var o := chat.squelette.get_bone_global_rest(os).origin
		f.store_line("%s %f %f %f" % [chat.squelette.get_bone_name(os), o.x, o.y, o.z])
	f.close()


func _releve() -> void:
	_n += 1
	if _n % _chaque != 0:
		return
	var m := chat._maille
	if _k == 0 and not FileAccess.file_exists(_dossier + "/peau.bin"):
		_peau()
	var v := PackedFloat32Array()
	for q in p._laisse._fil:
		v.append_array([q.x, q.y, q.z])
	for i in m.skin.get_bind_count():
		var os := chat.squelette.find_bone(m.skin.get_bind_name(i))
		if os < 0:
			os = m.skin.get_bind_bone(i)
		var t := (
			chat.squelette.global_transform
			* chat.squelette.get_bone_global_pose(os)
			* m.skin.get_bind_pose(i)
		)
		for q: Vector3 in [t.basis.x, t.basis.y, t.basis.z, t.origin]:
			v.append_array([q.x, q.y, q.z])
	for i in m.mesh.get_blend_shape_count():
		v.append(m.get_blend_shape_value(i))
	var nom := "%s/%s_%03d.bin" % [_dossier, OS.get_cmdline_user_args()[1], _k]
	var f := FileAccess.open(nom, FileAccess.WRITE)
	f.store_32(p._laisse._fil.size())
	f.store_buffer(v.to_byte_array())
	f.close()
	_k += 1
