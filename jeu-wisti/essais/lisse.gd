extends Node
## Mesure les à-coups : l'accélération de ses os d'une image à l'autre quand il change de posture.
## À lancer sans écran, avec --fixed-fps 60. Plus les nombres sont petits, plus c'est doux.
const PLAN := [
	["assis", 1.5],
	["patte", 2.0],
	["assis", 1.0],
	["couche", 2.0],
	["ventre", 2.5],
	["couche", 1.5],
	["debout", 1.5],
	["marche", 2.5],
	["debout", 1.0],
	["assis", 1.5],
]
const SUIVIS := ["tete", "bassin", "main.L", "pied.R", "queue5"]

var chat: Chat
var _etape := 0
var _t := 0.0
var _total := 0.0
var _delta := 0.0
var _places := {}
var _vitesses := {}
var _mesures := {}


func _ready() -> void:
	seed(3)
	chat = Chat.new()
	add_child(chat)
	chat.automatique = false
	chat.camera = Camera3D.new()
	add_child(chat.camera)
	chat.camera.position = Vector3(0, 0.4, 1.6)
	chat.vivant.modification_processed.connect(_mesure)
	for n in SUIVIS:
		_mesures[n] = []


func _process(delta: float) -> void:
	_delta = delta
	_t += delta
	_total += delta
	if _t <= PLAN[_etape][1]:
		return
	_t = 0.0
	_etape += 1
	if _etape == PLAN.size():
		_bilan()
		return
	if PLAN[_etape][0] == "marche":
		var but := chat.position + Vector3(0.9, 0, 0.6)
		chat.allure.suit(PackedVector3Array([but]), Chat.MARCHE)
	chat.va(PLAN[_etape][0], 0.7)


func _mesure() -> void:
	var s := chat.squelette
	for n in SUIVIS:
		var p := (s.global_transform * s.get_bone_global_pose(s.find_bone(n))).origin
		if _places.has(n) and _delta > 0.0:
			var v: Vector3 = (p - _places[n]) / _delta
			if _vitesses.has(n) and _total > 0.6:
				_mesures[n].append((v - _vitesses[n]).length() / _delta)
			_vitesses[n] = v
		_places[n] = p


func _bilan() -> void:
	set_process(false)
	for n: String in SUIVIS:
		var m: Array = _mesures[n]
		m.sort()
		print("%-8s au pire %5.1f m/s², 99 %% sous %5.1f" % [n, m[-1], m[int(m.size() * 0.99)]])
	get_tree().quit()
