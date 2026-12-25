class_name Reserve
extends Node
## Les plus gros fichiers de la maison, lus dès le départ par d'autres cœurs du téléphone, pendant
## que le jeu se met en place (project.godot, autoload). load() attend alors juste la fin.
## Trois seulement : chacun de plus coûte de la mémoire à la carte graphique (150 Mo pour vingt).

const FICHIERS: Array[String] = [
	"res://modeles/wisti.glb",
	"res://prive/visage.png",
	"res://decor/meubles.glb",
]

static var _demandes: Array[String] = []


func _init() -> void:
	for f in FICHIERS:
		if ResourceLoader.exists(f) and ResourceLoader.load_threaded_request(f) == OK:
			_demandes.append(f)


## Tout est installé : on ne les retient plus.
static func oublie() -> void:
	for f in _demandes:
		ResourceLoader.load_threaded_get(f)
	_demandes.clear()
