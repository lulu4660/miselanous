class_name Herbier
extends Resource
## L'herbe et les fleurs du quartier, par carrés de cinq mètres (atelier/quartier/range.gd).

## Les nombres d'une touffe : sa place (12), sa lumière (4), puis image, hasard, taille, hauteur.
const CASES := 20
const PETITE := 0.58  ## jusqu'à cette taille, une touffe s'efface au loin (herbe.gdshader)

@export var carres: Array[MultiMesh] = []
@export var grandes := PackedInt32Array()  ## dans chaque carré, combien se voient même de loin
@export var boites: Array[AABB] = []


## Les grandes d'abord : de loin, on ne dessine qu'elles.
func range_par_taille() -> void:
	grandes.clear()
	boites.clear()
	for mm in carres:
		var b := mm.buffer
		var bout := [PackedFloat32Array(), PackedFloat32Array()]
		var boite := AABB(Vector3(b[3], b[7], b[11]), Vector3.ZERO)
		for i in mm.instance_count:
			var t := b.slice(i * CASES, (i + 1) * CASES)
			bout[int(t[18] <= PETITE)].append_array(t)
			boite = boite.expand(Vector3(t[3], t[7], t[11]))
		grandes.append(bout[0].size() / CASES)
		boites.append(boite)
		mm.buffer = bout[0] + bout[1]
