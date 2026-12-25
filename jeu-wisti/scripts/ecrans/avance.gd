class_name Avance
extends Node
## Prépare en silence, pendant que tu regardes Wisti, tout ce que les écrans vont demander :
## ouvrir ses affaires ou la carte ne fait plus attendre l'image.

const DOSSIERS := ["res://textures/ui/", "res://sons/"]
const ENSEMBLE := 3  ## combien à la fois

static var _garde := {}  ## ce qui est prêt reste en mémoire

var _reste: Array[String] = []
var _en_route: Array[String] = []


func _ready() -> void:
	for d: String in DOSSIERS:
		for f in ResourceLoader.list_directory(d):
			if f.get_extension() in ["png", "wav", "ogg"] and not _garde.has(d + f):
				_reste.append(d + f)


func _process(_delta: float) -> void:
	for f: String in _en_route.duplicate():
		var ou := ResourceLoader.load_threaded_get_status(f)
		if ou == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_en_route.erase(f)
		if ou == ResourceLoader.THREAD_LOAD_LOADED:
			_garde[f] = ResourceLoader.load_threaded_get(f)
			break  # une seule par image : la carte graphique la reçoit sans se presser
	while _en_route.size() < ENSEMBLE and not _reste.is_empty():
		var f: String = _reste.pop_back()
		if ResourceLoader.load_threaded_request(f) == OK:
			_en_route.append(f)
	if _reste.is_empty() and _en_route.is_empty():
		queue_free()
